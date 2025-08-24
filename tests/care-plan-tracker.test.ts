import { describe, it, expect, beforeEach } from "vitest"

// Mock contract state for testing
let mockContractState = {
  residents: new Map(),
  carePlans: new Map(),
  medications: new Map(),
  administrationRecords: new Map(),
  authorizedStaff: new Set(),
  authorizedAdmins: new Set(),
  nextResidentId: 1,
  nextCarePlanId: 1,
  nextMedicationId: 1,
  nextAdminRecordId: 1,
}

// Mock contract functions
const mockContract = {
  registerResident: (name, admissionDate, careLevel, emergencyContact, medicalConditions, allergies, sender) => {
    if (!mockContractState.authorizedAdmins.has(sender)) {
      return { error: "ERR-NOT-AUTHORIZED" }
    }
    if (!name || name.length === 0) {
      return { error: "ERR-INVALID-INPUT" }
    }
    if (admissionDate <= 0) {
      return { error: "ERR-INVALID-INPUT" }
    }
    
    const residentId = mockContractState.nextResidentId
    mockContractState.residents.set(residentId, {
      name,
      admissionDate,
      careLevel,
      emergencyContact,
      medicalConditions,
      allergies,
      active: true,
    })
    mockContractState.nextResidentId += 1
    return { success: residentId }
  },
  
  createCarePlan: (residentId, planType, description, startDate, endDate, sender) => {
    if (!mockContractState.authorizedStaff.has(sender) && !mockContractState.authorizedAdmins.has(sender)) {
      return { error: "ERR-NOT-AUTHORIZED" }
    }
    if (!mockContractState.residents.has(residentId)) {
      return { error: "ERR-RESIDENT-NOT-FOUND" }
    }
    if (!planType || planType.length === 0) {
      return { error: "ERR-INVALID-INPUT" }
    }
    if (startDate <= 0 || endDate <= startDate) {
      return { error: "ERR-INVALID-INPUT" }
    }
    
    const carePlanId = mockContractState.nextCarePlanId
    mockContractState.carePlans.set(carePlanId, {
      residentId,
      planType,
      description,
      startDate,
      endDate,
      createdBy: sender,
      lastUpdated: Date.now(),
      active: true,
    })
    mockContractState.nextCarePlanId += 1
    return { success: carePlanId }
  },
  
  addMedication: (
      residentId,
      medicationName,
      dosage,
      frequency,
      route,
      prescriber,
      startDate,
      endDate,
      specialInstructions,
      sender,
  ) => {
    if (!mockContractState.authorizedStaff.has(sender) && !mockContractState.authorizedAdmins.has(sender)) {
      return { error: "ERR-NOT-AUTHORIZED" }
    }
    if (!mockContractState.residents.has(residentId)) {
      return { error: "ERR-RESIDENT-NOT-FOUND" }
    }
    if (!medicationName || medicationName.length === 0) {
      return { error: "ERR-INVALID-INPUT" }
    }
    if (startDate <= 0) {
      return { error: "ERR-INVALID-INPUT" }
    }
    
    const medicationId = mockContractState.nextMedicationId
    mockContractState.medications.set(medicationId, {
      residentId,
      medicationName,
      dosage,
      frequency,
      route,
      prescriber,
      startDate,
      endDate,
      specialInstructions,
      active: true,
    })
    mockContractState.nextMedicationId += 1
    return { success: medicationId }
  },
}

describe("Care Plan Tracker Contract", () => {
  beforeEach(() => {
    // Reset mock state before each test
    mockContractState = {
      residents: new Map(),
      carePlans: new Map(),
      medications: new Map(),
      administrationRecords: new Map(),
      authorizedStaff: new Set(["staff1"]),
      authorizedAdmins: new Set(["admin1"]),
      nextResidentId: 1,
      nextCarePlanId: 1,
      nextMedicationId: 1,
      nextAdminRecordId: 1,
    }
  })
  
  describe("Resident Management", () => {
    it("should register a new resident successfully", () => {
      const result = mockContract.registerResident(
          "John Doe",
          1640995200, // 2022-01-01
          "assisted-living",
          "Jane Doe - 555-1234",
          "Diabetes, Hypertension",
          "Penicillin",
          "admin1",
      )
      
      expect(result.success).toBe(1)
      expect(mockContractState.residents.get(1)).toEqual({
        name: "John Doe",
        admissionDate: 1640995200,
        careLevel: "assisted-living",
        emergencyContact: "Jane Doe - 555-1234",
        medicalConditions: "Diabetes, Hypertension",
        allergies: "Penicillin",
        active: true,
      })
    })
    
    it("should reject registration with empty name", () => {
      const result = mockContract.registerResident(
          "",
          1640995200,
          "assisted-living",
          "Jane Doe",
          "None",
          "None",
          "admin1",
      )
      expect(result.error).toBe("ERR-INVALID-INPUT")
    })
    
    it("should reject registration with invalid admission date", () => {
      const result = mockContract.registerResident(
          "John Doe",
          0,
          "assisted-living",
          "Jane Doe",
          "None",
          "None",
          "admin1",
      )
      expect(result.error).toBe("ERR-INVALID-INPUT")
    })
    
    it("should reject registration from unauthorized user", () => {
      const result = mockContract.registerResident(
          "John Doe",
          1640995200,
          "assisted-living",
          "Jane Doe",
          "None",
          "None",
          "unauthorized",
      )
      expect(result.error).toBe("ERR-NOT-AUTHORIZED")
    })
  })
  
  describe("Care Plan Management", () => {
    beforeEach(() => {
      // Add a resident for care plan tests
      mockContract.registerResident("John Doe", 1640995200, "assisted-living", "Jane Doe", "None", "None", "admin1")
    })
    
    it("should create a care plan successfully", () => {
      const result = mockContract.createCarePlan(
          1,
          "medication-management",
          "Daily medication administration and monitoring",
          1640995200,
          1672531200,
          "staff1",
      )
      
      expect(result.success).toBe(1)
      expect(mockContractState.carePlans.get(1)).toMatchObject({
        residentId: 1,
        planType: "medication-management",
        description: "Daily medication administration and monitoring",
        startDate: 1640995200,
        endDate: 1672531200,
        createdBy: "staff1",
        active: true,
      })
    })
    
    it("should reject care plan for non-existent resident", () => {
      const result = mockContract.createCarePlan(
          999,
          "medication-management",
          "Description",
          1640995200,
          1672531200,
          "staff1",
      )
      expect(result.error).toBe("ERR-RESIDENT-NOT-FOUND")
    })
    
    it("should reject care plan with invalid dates", () => {
      const result = mockContract.createCarePlan(
          1,
          "medication-management",
          "Description",
          1672531200,
          1640995200,
          "staff1",
      )
      expect(result.error).toBe("ERR-INVALID-INPUT")
    })
  })
  
  describe("Medication Management", () => {
    beforeEach(() => {
      mockContract.registerResident("John Doe", 1640995200, "assisted-living", "Jane Doe", "None", "None", "admin1")
    })
    
    it("should add medication successfully", () => {
      const result = mockContract.addMedication(
          1,
          "Metformin",
          "500mg",
          "twice daily",
          "oral",
          "Dr. Smith",
          1640995200,
          null,
          "Take with food",
          "staff1",
      )
      
      expect(result.success).toBe(1)
      expect(mockContractState.medications.get(1)).toMatchObject({
        residentId: 1,
        medicationName: "Metformin",
        dosage: "500mg",
        frequency: "twice daily",
        route: "oral",
        prescriber: "Dr. Smith",
        active: true,
      })
    })
    
    it("should reject medication for non-existent resident", () => {
      const result = mockContract.addMedication(
          999,
          "Metformin",
          "500mg",
          "twice daily",
          "oral",
          "Dr. Smith",
          1640995200,
          null,
          "Take with food",
          "staff1",
      )
      expect(result.error).toBe("ERR-RESIDENT-NOT-FOUND")
    })
    
    it("should reject medication with empty name", () => {
      const result = mockContract.addMedication(
          1,
          "",
          "500mg",
          "twice daily",
          "oral",
          "Dr. Smith",
          1640995200,
          null,
          "Take with food",
          "staff1",
      )
      expect(result.error).toBe("ERR-INVALID-INPUT")
    })
  })
})
